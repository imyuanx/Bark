import AppKit
import SwiftUI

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
        window.backgroundColor = .windowBackgroundColor
        window.contentView = NSHostingView(rootView: MessageListView(history: history))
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
        window.minSize = NSSize(width: 400, height: 360)
        window.maxSize = NSSize(width: 560, height: 760)
        window.setFrameAutosaveName("BarkMacSettings")
        settingsWindow = window
        return window
    }

    private func present(_ window: NSWindow) {
        if #available(macOS 14.0, *) {
            NSRunningApplication.current.activate(options: [.activateAllWindows, .activateIgnoringOtherApps])
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
        window.makeKeyAndOrderFront(nil)
        window.makeKey()
        window.makeFirstResponder(window.contentView)
    }
}
