import AppKit
import SwiftUI

enum WindowChrome {
    /// Distance from the top of the window to the content. The hidden title bar's
    /// safe area is ignored, so this is the only gap under the traffic lights.
    static let topInset: CGFloat = 26
}

final class PreferenceTabs: ObservableObject {
    enum Tab: Int {
        case notifications
        case server
        case settings
    }

    @Published var tab: Tab = .settings
}

final class WindowPresenter {
    private let model: AppModel
    private let history: ReceivedHistoryModel
    private let requestPermission: () -> Void
    private let tabs = PreferenceTabs()
    private var messageWindow: NSWindow?
    private var settingsWindow: NSWindow?

    init(model: AppModel, history: ReceivedHistoryModel, requestPermission: @escaping () -> Void) {
        self.model = model
        self.history = history
        self.requestPermission = requestPermission
    }

    func showMessages() {
        present(messageWindow ?? makeMessages())
    }

    func showSettings() {
        present(settingsWindow ?? makeSettings())
    }

    private func makeMessages() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 560),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Bark Mac"
        prepare(window)
        window.contentView = MovableHostingView(rootView: MessageListView(history: history))
        window.isReleasedWhenClosed = false
        window.center()
        window.minSize = NSSize(width: 360, height: 320)
        window.maxSize = NSSize(width: 640, height: 900)
        window.setFrameAutosaveName("BarkMacMessages")
        messageWindow = window
        return window
    }

    private func makeSettings() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 520),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Bark Mac 设置"
        prepare(window)
        window.contentView = MovableHostingView(
            rootView: MainWindowView(
                model: model,
                history: history,
                tabs: tabs,
                requestPermission: requestPermission
            )
        )
        window.isReleasedWhenClosed = false
        window.center()
        window.minSize = NSSize(width: 400, height: 360)
        window.maxSize = NSSize(width: 560, height: 760)
        window.setFrameAutosaveName("BarkMacSettings")
        settingsWindow = window
        return window
    }

    /// Hides the title text and the title-bar fill. `.titled` stays so the close,
    /// minimize, and zoom buttons remain, and the background can still drag the window.
    private func prepare(_ window: NSWindow) {
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true
        window.backgroundColor = .windowBackgroundColor
    }

    private func present(_ window: NSWindow) {
        let alreadyHere = window.isVisible && !window.isMiniaturized && window.isOnActiveSpace
        if alreadyHere {
            activate()
            window.makeKeyAndOrderFront(nil)
            focus(window)
            return
        }
        // A window already ordered in on another Space makes AppKit switch Spaces
        // on activate. Joining the active Space for this presentation, then pinning
        // with moveToActiveSpace, shows it here instead. canJoinAllSpaces is not kept,
        // so the window does not remain on every Space.
        let restored = window.collectionBehavior.subtracting([.canJoinAllSpaces, .moveToActiveSpace])
        window.collectionBehavior = restored.union([.canJoinAllSpaces, .fullScreenAuxiliary])
        if window.isVisible || window.isMiniaturized {
            window.orderOut(nil)
        }
        activate()
        window.makeKeyAndOrderFront(nil)
        focus(window)
        DispatchQueue.main.async {
            window.collectionBehavior = restored.union(.moveToActiveSpace)
        }
    }

    private func activate() {
        if #available(macOS 14.0, *) {
            NSRunningApplication.current.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func focus(_ window: NSWindow) {
        window.makeKey()
        window.makeFirstResponder(window.contentView)
    }
}

/// Empty areas of the SwiftUI content can drag the window. Controls still take their own clicks.
private final class MovableHostingView<Content: View>: NSHostingView<Content> {
    override var mouseDownCanMoveWindow: Bool { true }
}
