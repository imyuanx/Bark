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

/// One tab. Every segment, including the first and the last, uses this same
/// corner radius. There is no outer capsule with a different selection shape.
private final class TabSegmentButton: NSButton {
    static let cornerRadius: CGFloat = 8

    var isTabSelected = false {
        didSet { updateChrome() }
    }

    override func highlight(_ flag: Bool) {}

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateChrome()
    }

    func updateChrome() {
        wantsLayer = true
        layer?.cornerRadius = Self.cornerRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        let titleColor: NSColor
        if isTabSelected {
            layer?.backgroundColor = NSColor.controlAccentColor.cgColor
            titleColor = .white
        } else {
            layer?.backgroundColor = NSColor.labelColor.withAlphaComponent(0.08).cgColor
            titleColor = .labelColor
        }
        attributedTitle = NSAttributedString(
            string: title,
            attributes: [
                .foregroundColor: titleColor,
                .font: NSFont.systemFont(ofSize: NSFont.systemFontSize)
            ]
        )
    }
}

/// Separate rounded tabs in the preferences toolbar. Not an NSSegmentedControl:
/// current macOS redraws `.separated` as one capsule whose selection corners
/// stay square.
final class PreferenceToolbar: NSObject, NSToolbarDelegate {
    static let itemIdentifier = NSToolbarItem.Identifier("BarkMacTabs")
    private static let segmentSize = NSSize(width: 76, height: 28)
    private static let segmentGap: CGFloat = 6

    let tabs: PreferenceTabs
    private let control: NSStackView

    init(tabs: PreferenceTabs) {
        self.tabs = tabs
        let titles = [
            EverydayCopy.notificationField,
            EverydayCopy.serverField,
            EverydayCopy.settingsTab,
            EverydayCopy.advanced
        ]
        let width = Self.segmentSize.width * CGFloat(titles.count) + Self.segmentGap * CGFloat(titles.count - 1)
        let control = NSStackView(frame: NSRect(x: 0, y: 0, width: width, height: Self.segmentSize.height))
        self.control = control
        super.init()
        control.orientation = .horizontal
        control.spacing = Self.segmentGap
        control.alignment = .centerY
        control.distribution = .fill
        for (index, title) in titles.enumerated() {
            let button = TabSegmentButton(title: title, target: self, action: #selector(selectTab(_:)))
            button.tag = index
            button.isBordered = false
            button.focusRingType = .none
            button.setButtonType(.momentaryPushIn)
            button.bezelStyle = .inline
            button.translatesAutoresizingMaskIntoConstraints = false
            button.widthAnchor.constraint(equalToConstant: Self.segmentSize.width).isActive = true
            button.heightAnchor.constraint(equalToConstant: Self.segmentSize.height).isActive = true
            control.addArrangedSubview(button)
        }
        select(index: PreferenceTabs.Tab.notifications.rawValue)
    }

    func install(on window: NSWindow) {
        let toolbar = NSToolbar(identifier: "BarkMacPreferences")
        toolbar.delegate = self
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        toolbar.displayMode = .iconOnly
        toolbar.showsBaselineSeparator = false
        window.toolbar = toolbar
        window.toolbarStyle = .preference
        hideTitlebarSeparator(on: window)
    }

    /// macOS 26 still draws the titlebar line when `titlebarSeparatorStyle` is
    /// `.none`. On that release the line is removed by a transparent titlebar,
    /// which already matches the window background. Older systems keep an
    /// opaque titlebar and only clear the separator style.
    func hideTitlebarSeparator(on window: NSWindow) {
        window.titlebarSeparatorStyle = .none
        window.toolbar?.showsBaselineSeparator = false
        if #available(macOS 26.0, *) {
            window.titlebarAppearsTransparent = true
        }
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
        control.layoutSubtreeIfNeeded()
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

    private func select(index: Int) {
        for case let button as TabSegmentButton in control.arrangedSubviews {
            button.isTabSelected = button.tag == index
            button.updateChrome()
        }
    }

    @objc private func selectTab(_ sender: NSButton) {
        select(index: sender.tag)
        tabs.tab = PreferenceTabs.Tab(rawValue: sender.tag) ?? .notifications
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
        toolbar?.hideTitlebarSeparator(on: window)
        window.makeKeyAndOrderFront(nil)
        toolbar?.hideTitlebarSeparator(on: window)
        if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
