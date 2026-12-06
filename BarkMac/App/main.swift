import AppKit

/// Held for the whole process. `NSApplicationMain` does not create the
/// delegate when the principal class is `NSApplication` and there is no nib,
/// so `@main` on `AppDelegate` never reached `applicationDidFinishLaunching`.
private let barkMacDelegate = AppDelegate()

let application = NSApplication.shared
application.setActivationPolicy(.regular)
application.delegate = barkMacDelegate
application.run()
