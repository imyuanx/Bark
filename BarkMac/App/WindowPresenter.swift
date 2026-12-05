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

/// One capsule track. The selected segment is inset and uses radius
/// `height / 2`, so the first and last selections share the track's end caps.
/// Labels stay the system label color. The selection is not the accent color.
private final class CapsuleTabControl: NSView {
    static let segmentWidth: CGFloat = 76
    static let barHeight: CGFloat = 28
    private static let inset: CGFloat = 2

    let titles: [String]
    var selectedIndex = 0 {
        didSet { needsDisplay = true }
    }
    var onSelect: ((Int) -> Void)?

    init(titles: [String]) {
        self.titles = titles
        let width = Self.segmentWidth * CGFloat(titles.count)
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: Self.barHeight))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: Self.segmentWidth * CGFloat(max(titles.count, 1)), height: Self.barHeight)
    }

    override var isFlipped: Bool { true }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let track = bounds
        let trackRadius = track.height / 2
        NSColor.labelColor.withAlphaComponent(0.10).setFill()
        NSBezierPath(roundedRect: track, xRadius: trackRadius, yRadius: trackRadius).fill()

        let inner = track.insetBy(dx: Self.inset, dy: Self.inset)
        let count = max(titles.count, 1)
        let segmentWidth = inner.width / CGFloat(count)
        let selection = NSRect(
            x: inner.minX + segmentWidth * CGFloat(selectedIndex),
            y: inner.minY,
            width: segmentWidth,
            height: inner.height
        )
        // Radius equals half the selection height, which is the track radius minus
        // the inset. End segments therefore follow the capsule instead of sitting
        // inside it with square corners.
        let selectionRadius = selection.height / 2
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.16)
        shadow.shadowOffset = NSSize(width: 0, height: 0.5)
        shadow.shadowBlurRadius = 0.5
        shadow.set()
        NSColor.controlBackgroundColor.setFill()
        NSBezierPath(roundedRect: selection, xRadius: selectionRadius, yRadius: selectionRadius).fill()
        NSGraphicsContext.restoreGraphicsState()

        let font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraph
        ]
        for (index, title) in titles.enumerated() {
            let rect = NSRect(
                x: inner.minX + segmentWidth * CGFloat(index),
                y: inner.minY,
                width: segmentWidth,
                height: inner.height
            )
            let textSize = (title as NSString).size(withAttributes: attributes)
            let textRect = NSRect(
                x: rect.minX,
                y: rect.midY - textSize.height / 2,
                width: rect.width,
                height: textSize.height
            )
            (title as NSString).draw(in: textRect, withAttributes: attributes)
        }
    }

    override func mouseDown(with event: NSEvent) {
        select(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        select(at: convert(event.locationInWindow, from: nil))
    }

    private func select(at point: NSPoint) {
        guard !titles.isEmpty, bounds.contains(point) else {
            return
        }
        let index = min(titles.count - 1, max(0, Int(point.x / bounds.width * CGFloat(titles.count))))
        guard index != selectedIndex else {
            return
        }
        selectedIndex = index
        onSelect?(index)
    }
}

/// One capsule in the preferences toolbar. Not NSSegmentedControl: macOS 26
/// draws that control's selection with tighter corners than the track.
final class PreferenceToolbar: NSObject, NSToolbarDelegate {
    static let itemIdentifier = NSToolbarItem.Identifier("BarkMacTabs")

    let tabs: PreferenceTabs
    private let control: CapsuleTabControl

    init(tabs: PreferenceTabs) {
        self.tabs = tabs
        let control = CapsuleTabControl(titles: [
            EverydayCopy.notificationField,
            EverydayCopy.serverField,
            EverydayCopy.settingsTab,
            EverydayCopy.advanced
        ])
        self.control = control
        super.init()
        control.onSelect = { [weak self] index in
            self?.tabs.tab = PreferenceTabs.Tab(rawValue: index) ?? .notifications
        }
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
        let size = control.intrinsicContentSize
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
