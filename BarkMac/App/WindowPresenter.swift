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

private final class NoDragView: NSView {
    override var mouseDownCanMoveWindow: Bool { false }
}

private final class NoDragLabel: NSTextField {
    override var mouseDownCanMoveWindow: Bool { false }
}

/// Selected segment. The titlebar is already Liquid Glass; this view is the
/// clicked item, not a flat fill on top of it. `cornerRadius == height / 2`
/// makes the first and last caps semicircles.
@available(macOS 26.0, *)
private final class NoDragGlassEffectView: NSGlassEffectView {
    override var mouseDownCanMoveWindow: Bool { false }
}

/// Capsule tab control. The selected segment is an `NSGlassEffectView` whose
/// content is the label. There is no painted track.
private final class CapsuleTabControl: NSView {
    static let segmentWidth: CGFloat = 76
    static let barHeight: CGFloat = 28

    let titles: [String]
    var selectedIndex = 0 {
        didSet { needsLayout = true }
    }
    var onSelect: ((Int) -> Void)?

    private let labels: [NoDragLabel]
    private let glassContent = NoDragView()
    private var selectionGlass: NSView?
    private var didInstallGlass = false
    private var glassLeading: NSLayoutConstraint?
    private var glassWidth: NSLayoutConstraint?
    private var glassHeight: NSLayoutConstraint?
    private var contentWidth: NSLayoutConstraint?
    private var contentHeight: NSLayoutConstraint?

    init(titles: [String]) {
        self.titles = titles
        self.labels = titles.map { title in
            let label = NoDragLabel(frame: .zero)
            label.stringValue = title
            label.alignment = .center
            label.font = NSFont.systemFont(ofSize: NSFont.systemFontSize)
            label.textColor = .labelColor
            label.isBezeled = false
            label.isBordered = false
            label.isEditable = false
            label.isSelectable = false
            label.drawsBackground = false
            label.lineBreakMode = .byClipping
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
        installGlassIfNeeded()
        let rect = segmentRect(selectedIndex)
        if #available(macOS 26.0, *), let glass = selectionGlass as? NSGlassEffectView {
            glass.cornerRadius = rect.height / 2
            glassLeading?.constant = rect.minX
            glassWidth?.constant = rect.width
            glassHeight?.constant = rect.height
            contentWidth?.constant = rect.width
            contentHeight?.constant = rect.height
            glass.layer?.masksToBounds = true
            if glass.contentView !== glassContent {
                glass.contentView = glassContent
            }
        } else if let glass = selectionGlass {
            glass.frame = rect
            glass.layer?.cornerRadius = rect.height / 2
            glass.layer?.masksToBounds = true
        }
        for (index, label) in labels.enumerated() {
            let segment = segmentRect(index)
            if index == selectedIndex, selectionGlass != nil, glassContent.superview != nil {
                if label.superview !== glassContent {
                    label.removeFromSuperview()
                    glassContent.addSubview(label)
                }
                label.frame = CGRect(x: 0, y: 0, width: rect.width, height: rect.height)
            } else {
                if label.superview !== self {
                    label.removeFromSuperview()
                }
                addSubview(label)
                label.frame = segment
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        select(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseDragged(with event: NSEvent) {
        select(at: convert(event.locationInWindow, from: nil))
    }

    private func installGlassIfNeeded() {
        guard !didInstallGlass else { return }
        didInstallGlass = true
        if #available(macOS 26.0, *) {
            let glass = NoDragGlassEffectView()
            glass.style = .regular
            glassContent.translatesAutoresizingMaskIntoConstraints = false
            glass.contentView = glassContent
            glass.translatesAutoresizingMaskIntoConstraints = false
            let contentWidth = glassContent.widthAnchor.constraint(equalToConstant: Self.segmentWidth)
            let contentHeight = glassContent.heightAnchor.constraint(equalToConstant: Self.barHeight)
            contentWidth.isActive = true
            contentHeight.isActive = true
            self.contentWidth = contentWidth
            self.contentHeight = contentHeight
            glass.setContentHuggingPriority(.required, for: .horizontal)
            glass.setContentCompressionResistancePriority(.required, for: .horizontal)
            let width = glass.widthAnchor.constraint(equalToConstant: Self.segmentWidth)
            let height = glass.heightAnchor.constraint(equalToConstant: Self.barHeight)
            width.isActive = true
            height.isActive = true
            selectionGlass = glass
            addSubview(glass, positioned: .below, relativeTo: labels.first)
            let leading = glass.leadingAnchor.constraint(equalTo: leadingAnchor)
            leading.isActive = true
            glass.topAnchor.constraint(equalTo: topAnchor).isActive = true
            glassLeading = leading
            glassWidth = width
            glassHeight = height
        } else {
            let effect = NSVisualEffectView()
            effect.material = .hudWindow
            effect.blendingMode = .withinWindow
            effect.state = .followsWindowActiveState
            effect.wantsLayer = true
            effect.layer?.masksToBounds = true
            selectionGlass = effect
            addSubview(effect, positioned: .below, relativeTo: labels.first)
        }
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
