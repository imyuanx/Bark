import AppKit
import SwiftUI

final class WindowPresenter {
    private let model: AppModel
    private let requestPermission: () -> Void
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
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Bark Mac"
        window.backgroundColor = .windowBackgroundColor
        window.contentView = NSHostingView(
            rootView: MainWindowView(model: model, requestPermission: requestPermission)
        )
        window.isReleasedWhenClosed = false
        window.center()
        window.minSize = NSSize(width: 380, height: 480)
        window.maxSize = NSSize(width: 480, height: 900)
        window.setFrameAutosaveName("BarkMacWindow")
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
