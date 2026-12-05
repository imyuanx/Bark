import AppKit
import SwiftUI

final class PreferenceTabs: ObservableObject {
    enum Tab: Int {
        case notifications
        case server
        case settings
        case advanced
    }

    @Published var tab: Tab = .notifications
}

/// Centered segmented control in the preferences toolbar. The hairline under
/// that bar is turned off.
final class PreferenceToolbar: NSObject, NSToolbarDelegate {
    static let itemIdentifier = NSToolbarItem.Identifier("BarkMacTabs")

    let tabs: PreferenceTabs
    private let control: NSSegmentedControl

    init(tabs: PreferenceTabs) {
        self.tabs = tabs
        let control = NSSegmentedControl()
        self.control = control
        super.init()
        let titles = [
            EverydayCopy.notificationField,
            EverydayCopy.serverField,
            EverydayCopy.settingsTab,
            EverydayCopy.advanced
        ]
        control.segmentCount = titles.count
        control.trackingMode = .selectOne
        control.segmentStyle = .separated
        control.segmentDistribution = .fillEqually
        control.controlSize = .regular
        for (index, title) in titles.enumerated() {
            control.setLabel(title, forSegment: index)
            control.setWidth(68, forSegment: index)
        }
        control.selectedSegment = PreferenceTabs.Tab.notifications.rawValue
        control.target = self
        control.action = #selector(selectSegment(_:))
    }

    func install(on window: NSWindow) {
        let toolbar = NSToolbar(identifier: "BarkMacPreferences")
        toolbar.delegate = self
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        toolbar.displayMode = .iconOnly
        window.toolbar = toolbar
        window.toolbarStyle = .preference
        window.titlebarSeparatorStyle = .none
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        guard itemIdentifier == Self.itemIdentifier else {
            return nil
        }
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        let size = control.fittingSize
        control.frame = NSRect(origin: .zero, size: size)
        item.view = control
        item.minSize = size
        item.maxSize = size
        return item
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.itemIdentifier]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [Self.itemIdentifier]
    }

    @objc private func selectSegment(_ sender: NSSegmentedControl) {
        tabs.tab = PreferenceTabs.Tab(rawValue: sender.selectedSegment) ?? .notifications
    }
}

final class WindowPresenter {
    private let model: AppModel
    private let requestPermission: () -> Void
    private let tabs = PreferenceTabs()
    private var toolbar: PreferenceToolbar?
    private var mainWindow: NSWindow?

    init(model: AppModel, requestPermission: @escaping () -> Void) {
        self.model = model
        self.requestPermission = requestPermission
    }

    func showMain() {
        let window = mainWindow ?? makeMain()
        mainWindow = window
        present(window)
    }

    private func makeMain() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 300),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Bark Mac"
        window.backgroundColor = .windowBackgroundColor
        window.contentView = NSHostingView(
            rootView: MainWindowView(model: model, tabs: tabs, requestPermission: requestPermission)
        )
        window.isReleasedWhenClosed = false
        window.center()
        window.minSize = NSSize(width: 440, height: 260)
        window.maxSize = NSSize(width: 480, height: 360)
        window.setFrameAutosaveName("BarkMacPreference")
        let bar = PreferenceToolbar(tabs: tabs)
        bar.install(on: window)
        toolbar = bar
        return window
    }

    private func present(_ window: NSWindow) {
        window.makeKeyAndOrderFront(nil)
        if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
