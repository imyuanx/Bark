import AppKit
import SwiftUI

final class PreferenceTabs: ObservableObject {
    enum Tab: Int {
        case history
        case notifications
        case server
        case settings
    }

    @Published var tab: Tab = .history
}

private final class CenteredTextFieldCell: NSTextFieldCell {
    override func titleRect(forBounds rect: NSRect) -> NSRect {
        verticallyCentered(super.titleRect(forBounds: rect))
    }

    override func drawingRect(forBounds rect: NSRect) -> NSRect {
        verticallyCentered(super.drawingRect(forBounds: rect))
    }

    private func verticallyCentered(_ rect: NSRect) -> NSRect {
        let font = self.font ?? NSFont.systemFont(ofSize: NSFont.systemFontSize)
        let textHeight = font.boundingRectForFont.height
        let delta = (rect.height - textHeight) / 2
        guard delta > 0 else { return rect }
        return NSRect(x: rect.minX, y: rect.minY + floor(delta), width: rect.width, height: ceil(textHeight))
    }
}

private final class NoDragLabel: NSTextField {
    override var mouseDownCanMoveWindow: Bool { false }
}

/// Capsule tab control. Titles never leave their slots. The selected slot is
/// a light knob drawn in the control, so it stays visible on the glass title bar.
private final class CapsuleTabControl: NSView {
    static let segmentWidth: CGFloat = 76
    static let barHeight: CGFloat = 28

    let titles: [String]
    var selectedIndex = 0 {
        didSet {
            needsLayout = true
            needsDisplay = true
        }
    }
    var onSelect: ((Int) -> Void)?

    private let labels: [NoDragLabel]

    init(titles: [String]) {
        self.titles = titles
        self.labels = titles.map { title in
            let cell = CenteredTextFieldCell(textCell: title)
            cell.alignment = .center
            cell.font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
            cell.textColor = .labelColor
            cell.isBordered = false
            cell.isBezeled = false
            cell.drawsBackground = false
            cell.lineBreakMode = .byClipping
            let label = NoDragLabel(frame: .zero)
            label.cell = cell
            label.stringValue = title
            label.alignment = .center
            label.isBezeled = false
            label.isBordered = false
            label.isEditable = false
            label.isSelectable = false
            label.drawsBackground = false
            return label
        }
        let width = Self.segmentWidth * CGFloat(max(titles.count, 1))
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: Self.barHeight))
        for label in labels {
            addSubview(label)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var mouseDownCanMoveWindow: Bool { false }

    override var intrinsicContentSize: NSSize {
        NSSize(width: Self.segmentWidth * CGFloat(max(titles.count, 1)), height: Self.barHeight)
    }

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return bounds.contains(local) ? self : nil
    }

    override func layout() {
        super.layout()
        for (index, label) in labels.enumerated() {
            if label.superview !== self {
                label.removeFromSuperview()
                addSubview(label)
            }
            placeLabel(label, at: index)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let track = bounds
        let trackRadius = track.height / 2
        NSColor.labelColor.withAlphaComponent(0.10).setFill()
        NSBezierPath(roundedRect: track, xRadius: trackRadius, yRadius: trackRadius).fill()

        let selection = segmentRect(selectedIndex).insetBy(dx: 3, dy: 3)
        guard selection.width > 0, selection.height > 0 else { return }
        let selectionRadius = selection.height / 2
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
        shadow.shadowOffset = NSSize(width: 0, height: 1)
        shadow.shadowBlurRadius = 1.5
        shadow.set()
        NSColor.controlBackgroundColor.setFill()
        NSBezierPath(roundedRect: selection, xRadius: selectionRadius, yRadius: selectionRadius).fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    private func placeLabel(_ label: NoDragLabel, at index: Int) {
        let segment = segmentRect(index)
        let selected = index == selectedIndex
        let font = NSFont.systemFont(
            ofSize: NSFont.systemFontSize,
            weight: selected ? .semibold : .regular
        )
        label.font = font
        (label.cell as? NSTextFieldCell)?.font = font
        let textHeight = ceil(font.boundingRectForFont.height)
        label.frame = NSRect(
            x: segment.minX,
            y: segment.midY - textHeight / 2,
            width: segment.width,
            height: textHeight
        )
    }

    override func mouseDown(with event: NSEvent) {
        select(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        select(at: convert(event.locationInWindow, from: nil))
    }

    private func segmentRect(_ index: Int) -> NSRect {
        let count = max(titles.count, 1)
        let width = bounds.width / CGFloat(count)
        return NSRect(x: width * CGFloat(index), y: 0, width: width, height: bounds.height)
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
            EverydayCopy.historyTab,
            EverydayCopy.notificationField,
            EverydayCopy.serverField,
            EverydayCopy.settingsTab
        ])
        self.control = control
        super.init()
        control.onSelect = { [weak self] index in
            self?.tabs.tab = PreferenceTabs.Tab(rawValue: index) ?? .history
        }
    }

    func select(_ tab: PreferenceTabs.Tab) {
        tabs.tab = tab
        control.selectedIndex = tab.rawValue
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
    private let history: ReceivedHistoryModel
    private let requestPermission: () -> Void
    private let tabs = PreferenceTabs()
    private var toolbar: PreferenceToolbar?
    private var mainWindow: NSWindow?

    init(model: AppModel, history: ReceivedHistoryModel, requestPermission: @escaping () -> Void) {
        self.model = model
        self.history = history
        self.requestPermission = requestPermission
    }

    func showMain() {
        let window = mainWindow ?? makeMain()
        mainWindow = window
        present(window)
    }

    /// Widget and notification taps land on the received list.
    func showHistory() {
        showMain()
        toolbar?.select(.history)
    }

    private func makeMain() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 440),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Bark Mac"
        window.backgroundColor = .windowBackgroundColor
        window.contentView = NSHostingView(
            rootView: MainWindowView(
                model: model,
                history: history,
                tabs: tabs,
                requestPermission: requestPermission
            )
        )
        window.isReleasedWhenClosed = false
        window.center()
        window.minSize = NSSize(width: 440, height: 320)
        window.maxSize = NSSize(width: 640, height: 720)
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
